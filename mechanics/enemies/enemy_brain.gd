@tool
class_name EnemyBrain
extends RefCounted
## What one enemy does, moment by moment. It moves nothing itself: whoever owns it (the enemy in the game,
## the trial in the editor) reads "velocity", moves it, and writes the new place back into "at".

enum State { CALM, CHASE, READY, HIT, RECOVER, STUNNED, DEAD }

signal attack_begins(attack: EnemyAttack)
## The attack touched the player.
signal hits(attack: EnemyAttack, way: Vector2)
signal touched(damage: int, way: Vector2)
signal shoots(attack: EnemyAttack, way: Vector2)
signal dies

var def: EnemyDef
var at := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := Vector2.DOWN
var health := 1
var state := State.CALM
## Seconds in this state.
var time := 0.0
var attack: EnemyAttack
## Can it see from here to there? (from, to) -> bool
var sees := Callable()
## Where to walk next to get there? (from, to) -> Vector2
var way_to := Callable()

var _rests := PackedFloat32Array()
var _pause := 0.0
var _hit_done := false
var _unseen := 0.0
var _home := Vector2.ZERO
var _wander := Vector2.ZERO
var _wander_time := 0.0
var _pushed := Vector2.ZERO
var _last_seen := Vector2.ZERO


func _init(of: EnemyDef, where := Vector2.ZERO) -> void:
	def = of
	at = where
	_home = where
	health = def.health
	_rests.resize(def.attacks.size())


func step(delta: float, player: Vector2, player_body: float, player_lives := true) -> void:
	if state == State.DEAD:
		velocity = Vector2.ZERO
		return
	time += delta
	_pause -= delta
	for i in _rests.size():
		_rests[i] -= delta
	var seen := player_lives and _sees(player)
	velocity = Vector2.ZERO
	match state:
		State.CALM:
			if seen:
				_go(State.CHASE)
			elif def.before == EnemyDef.Before.WANDERS:
				_walk_around(delta)
		State.CHASE:
			_chase(delta, player, seen)
		State.READY:
			if attack.follows and seen:
				_look(player)
			if time >= attack.ready_time:
				_go(State.HIT)
				_hit_done = false
				if attack.kind == EnemyAttack.Kind.SHOT:
					for way in attack.shot_ways(facing):
						shoots.emit(attack, way)
		State.HIT:
			if attack.kind == EnemyAttack.Kind.DASH:
				velocity = facing * attack.reach / maxf(attack.hit_time, 0.01)
			if not _hit_done and player_lives and attack.touches(at, facing, def.body, player, player_body):
				_hit_done = true
				hits.emit(attack, _to(player))
			if time >= attack.hit_time:
				_go(State.RECOVER)
		State.RECOVER:
			if time >= attack.recover_time:
				_pause = def.pause
				attack = null
				_go(State.CHASE)
		State.STUNNED:
			if time >= def.stunned:
				_go(State.CHASE)
	if def.touch_damage > 0 and player_lives and at.distance_to(player) < def.body + player_body - 2.0:
		touched.emit(def.touch_damage, _to(player))
	# Being pushed fades within a moment.
	velocity += _pushed
	_pushed = _pushed.move_toward(Vector2.ZERO, _pushed.length() * minf(delta * 14.0, 1.0) + delta * 20.0)


## push: how far, in pixels.
func hurt(damage: int, push := Vector2.ZERO) -> void:
	if state == State.DEAD:
		return
	health -= damage
	_pushed = push * def.pushed * 14.0
	_unseen = 0.0
	_last_seen = at - push
	if health <= 0:
		health = 0
		_go(State.DEAD)
		dies.emit()
	elif def.stunned > 0.0:
		attack = null
		_go(State.STUNNED)
	elif state == State.CALM:
		_go(State.CHASE)


## 0 - 1: how far the getting ready has come.
func readiness() -> float:
	return clampf(time / maxf(attack.ready_time, 0.01), 0.0, 1.0) if state == State.READY else 0.0


func picture() -> Texture2D:
	if attack and state == State.READY and attack.ready_picture:
		return attack.ready_picture
	if attack and state == State.HIT and attack.hit_picture:
		return attack.hit_picture
	return def.picture


func _go(to: State) -> void:
	state = to
	time = 0.0


func _to(where: Vector2) -> Vector2:
	return at.direction_to(where) if at.distance_squared_to(where) > 1.0 else facing


func _look(where: Vector2) -> void:
	facing = _to(where)


func _sees(player: Vector2) -> bool:
	# Once it is after the player it does not lose them right at the edge.
	var far := def.sight if state == State.CALM else def.sight * 1.4
	return at.distance_to(player) <= far and (not sees.is_valid() or sees.call(at, player))


func _chase(delta: float, player: Vector2, seen: bool) -> void:
	_unseen = 0.0 if seen else _unseen + delta
	if seen:
		_last_seen = player
	elif _unseen > def.gives_up_after:
		_home = at
		_go(State.CALM)
		return
	_look(player if seen else _last_seen)
	var far := at.distance_to(player)
	if seen and _pause <= 0.0:
		var next := _pick_attack(far)
		if next:
			attack = next
			_rests[def.attacks.find(next)] = next.total_time() + next.rest_time
			_go(State.READY)
			attack_begins.emit(next)
			return
	var goal := player if seen or _unseen < 1.0 else _last_seen
	if seen and def.keeps_distance > 0.0:
		if far < def.keeps_distance * 0.75:
			velocity = -_to(player) * def.speed
			return
		if far < def.keeps_distance:
			return
	# Standing right on top of the player helps nobody.
	if far > def.body + 10.0 or not seen:
		var next_point: Vector2 = way_to.call(at, goal) if way_to.is_valid() else goal
		if at.distance_to(next_point) > 4.0:
			velocity = at.direction_to(next_point) * def.speed


func _pick_attack(far: float) -> EnemyAttack:
	var able: Array[EnemyAttack] = []
	var sum := 0.0
	for i in def.attacks.size():
		var it := def.attacks[i] as EnemyAttack
		if it and i < _rests.size() and _rests[i] <= 0.0 and far >= it.from_distance and far <= it.to_distance and it.weight > 0.0:
			able.append(it)
			sum += it.weight
	var ticket := randf() * sum
	for it in able:
		ticket -= it.weight
		if ticket <= 0.0:
			return it
	return null


func _walk_around(delta: float) -> void:
	_wander_time -= delta
	if _wander_time <= 0.0:
		_wander_time = randf_range(0.8, 2.2)
		_wander = Vector2.ZERO
		if randf() < 0.6:
			_wander = Vector2.from_angle(randf() * TAU)
			# Stays around the place where it was put.
			if at.distance_to(_home) > 90.0:
				_wander = at.direction_to(_home)
	velocity = _wander * def.speed * 0.4
	if _wander:
		facing = _wander
