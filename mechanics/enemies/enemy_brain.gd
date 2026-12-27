@tool
class_name EnemyBrain
extends RefCounted
## What one enemy does, moment by moment. It moves nothing itself: whoever owns it (the enemy in the game,
## the trial in the editor) reads "velocity", moves it, and writes the new place back into "at".
## What its attacks do to the player is worked out by Fight.

enum State { CALM, CHASE, READY, HIT, RECOVER, STUNNED, DEAD, CHANGES }

## Attacks that follow each other, at most this many.
const LONGEST_CHAIN := 8

signal attack_begins(who: EnemyBrain, attack: EnemyAttack)
## The attack touched the player.
signal hits(who: EnemyBrain, attack: EnemyAttack, way: Vector2)
signal touched(who: EnemyBrain, way: Vector2)
signal shoots(who: EnemyBrain, attack: EnemyAttack, way: Vector2)
## Places on the floor, around the player; or enemies that are called.
signal casts(who: EnemyBrain, attack: EnemyAttack)
signal phase_begins(who: EnemyBrain, phase: EnemyPhase)
signal notices(who: EnemyBrain)
## Sent by Fight, after everything its death sets off.
signal dies(who: EnemyBrain)

var def: EnemyDef
var at := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := Vector2.DOWN
var health := 1
var state := State.CALM
## Seconds in this state.
var time := 0.0
var attack: EnemyAttack
## Where a jump ends.
var goal := Vector2.ZERO
## 0: the start, 1: the first of def.phases...
var phase := 0
var effects := EffectsOn.new()
## Power -> seconds until it can happen again. Used by Fight.
var rests := {}
## Somebody who was called by another one.
var is_called := false
## Can it see from here to there? (from, to) -> bool
var sees := Callable()
## Where to walk next to get there? (from, to) -> Vector2
var way_to := Callable()

var _rests := PackedFloat32Array()
var _pause := 0.0
var _hit_done := false
var _bursts := 0
var _chain := 0
var _unseen := 0.0
var _home := Vector2.ZERO
var _wander := Vector2.ZERO
var _wander_time := 0.0
var _pushed := Vector2.ZERO
var _last_seen := Vector2.ZERO
var _age := randf() * 10.0
var _side := 1.0 if randf() < 0.5 else -1.0


func _init(of: EnemyDef, where := Vector2.ZERO) -> void:
	def = of
	at = where
	_home = where
	health = def.health
	_rests.resize(def.attacks.size())


func step(delta: float, player: Vector2, player_body: float, player_lives := true) -> void:
	velocity = Vector2.ZERO
	if state == State.DEAD:
		return
	_age += delta
	_pause -= delta
	for i in _rests.size():
		_rests[i] -= delta
	if effects.is_stopped() and not is_in_air():
		if state == State.READY or state == State.HIT:
			attack = null
			_go(State.CHASE)
		_slide(delta)
		return
	if state == State.READY or state == State.HIT or state == State.RECOVER:
		delta *= tempo()
	time += delta
	var seen := player_lives and _sees(player)
	match state:
		State.CALM:
			if seen:
				notice()
			elif def.before == EnemyDef.Before.WANDERS:
				_walk_around(delta)
		State.CHASE:
			_chase(delta, player, seen)
		State.READY:
			if attack.follows and seen:
				_look(player)
			if time >= attack.ready_time:
				_begin_hit(player)
		State.HIT:
			_hit(player, player_body, player_lives)
		State.RECOVER:
			if time >= attack.recover_time:
				_pause = def.pause / tempo()
				attack = null
				_go(State.CHASE)
		State.STUNNED:
			if time >= def.stunned:
				_go(State.CHASE)
		State.CHANGES:
			if time >= _now_phase().change_time:
				_go(State.CHASE)
	if (def.touch_damage > 0 or def.touch_effect) and player_lives and not is_in_air() and not is_hidden() and state != State.CHANGES and at.distance_to(player) < def.body + player_body - 2.0:
		touched.emit(self, _to(player))
	_slide(delta)


## Being pushed fades within a moment.
func _slide(delta: float) -> void:
	if _pushed == Vector2.ZERO:
		return
	velocity += _pushed
	_pushed = _pushed.move_toward(Vector2.ZERO, _pushed.length() * minf(delta * 14.0, 1.0) + delta * 20.0)


# --- Being hurt ---------------------------------------------------------------


## push: how far, in pixels. stops: a hit interrupts it; poison does not.
func hurt(damage: int, push := Vector2.ZERO, stops := true) -> void:
	if state == State.DEAD:
		return
	health = maxi(health - damage, 0)
	if push:
		_pushed = push * def.pushed * 14.0
		_last_seen = at - push
	_unseen = 0.0
	if health <= 0:
		_go(State.DEAD)
		return
	if _change_phase():
		return
	if stops and def.stunned > 0.0 and not is_in_air():
		attack = null
		_go(State.STUNNED)
	elif state == State.CALM:
		notice()


## The last phase whose health it has reached. Returns true if a new one begins.
func _change_phase() -> bool:
	var now := phase
	for i in def.phases.size():
		if def.phases[i] and float(health) / def.health <= def.phases[i].below:
			now = maxi(now, i + 1)
	if now == phase:
		return false
	phase = now
	attack = null
	_go(State.CHANGES)
	phase_begins.emit(self, _now_phase())
	return true


func _now_phase() -> EnemyPhase:
	if phase == 0:
		return null
	return def.phases[phase - 1] if phase <= def.phases.size() else null


## A number of the phase it is in, 1 at the start.
func of_phase(key: String) -> float:
	var now := _now_phase()
	return now.get(key) if now else 1.0


func tempo() -> float:
	return maxf(of_phase("tempo") * effects.tempo(), 0.05) if phase or effects.active else 1.0


## × damage of everything it does.
func strength() -> float:
	return of_phase("damage") * effects.does()


func is_in_air() -> bool:
	return state == State.HIT and attack != null and attack.kind == EnemyAttack.Kind.JUMP


func is_hidden() -> bool:
	return state == State.CALM and def.before == EnemyDef.Before.HIDES


func is_untouchable() -> bool:
	return state == State.DEAD or state == State.CHANGES or is_in_air()


## Does its shield stop something that comes this way?
func is_shielded(way: Vector2) -> bool:
	if def.shield <= 0.0 or way == Vector2.ZERO or state in [State.HIT, State.RECOVER, State.STUNNED, State.CHANGES] or effects.is_stopped():
		return false
	return absf(facing.angle_to(-way)) <= deg_to_rad(def.shield) / 2.0


# --- Attacks ------------------------------------------------------------------


func _begin_hit(player: Vector2) -> void:
	_go(State.HIT)
	_hit_done = false
	_bursts = 0
	match attack.kind:
		EnemyAttack.Kind.JUMP:
			goal = at + (player - at).limit_length(attack.to_distance)
		EnemyAttack.Kind.GROUND, EnemyAttack.Kind.SUMMON:
			casts.emit(self, attack)


func _hit(player: Vector2, player_body: float, player_lives: bool) -> void:
	var lands := time >= attack.hit_length()
	match attack.kind:
		EnemyAttack.Kind.DASH:
			velocity = facing * attack.reach / maxf(attack.hit_time, 0.01) * tempo()
		EnemyAttack.Kind.JUMP:
			velocity = (goal - at) / maxf(attack.hit_time - time, 0.03) * tempo()
		EnemyAttack.Kind.SHOT:
			while _bursts < attack.bursts and time >= _bursts * attack.burst_gap:
				for way in attack.shot_ways(facing.rotated(deg_to_rad(attack.burst_turn * _bursts))):
					shoots.emit(self, attack, way)
				_bursts += 1
	var can_hit := attack.kind != EnemyAttack.Kind.JUMP or lands
	if can_hit and not _hit_done and player_lives and attack.touches(at, facing, def.body, player, player_body):
		_hit_done = true
		hits.emit(self, attack, _to(player))
	if not lands or state != State.HIT:
		return
	var next := def.attack_named(attack.then) if attack.then else null
	if next and player_lives and _chain < LONGEST_CHAIN and next.is_in_phase(phase) and randf() < attack.then_chance:
		_chain += 1
		_look(player)
		_begin(next)
	else:
		_go(State.RECOVER)


func _begin(next: EnemyAttack) -> void:
	attack = next
	_rests[def.attacks.find(next)] = next.total_time() + next.rest_time
	_go(State.READY)
	attack_begins.emit(self, next)


## 0 - 1: how far the getting ready has come.
func readiness() -> float:
	return clampf(time / maxf(attack.ready_time, 0.01), 0.0, 1.0) if state == State.READY else 0.0


## Jumping: how high above the floor, 0 - 1.
func height() -> float:
	return sin(clampf(time / maxf(attack.hit_time, 0.01), 0.0, 1.0) * PI) if is_in_air() else 0.0


func picture() -> Texture2D:
	if is_hidden():
		return def.hidden_picture
	if attack and state == State.READY and attack.ready_picture:
		return attack.ready_picture
	if attack and state == State.HIT and attack.hit_picture:
		return attack.hit_picture
	var now := _now_phase()
	return now.picture if now and now.picture else def.picture


func _go(to: State) -> void:
	state = to
	time = 0.0


# --- Seeing and walking -------------------------------------------------------


func _to(where: Vector2) -> Vector2:
	return at.direction_to(where) if at.distance_squared_to(where) > 1.0 else facing


func _look(where: Vector2) -> void:
	facing = _to(where)


## It knows about the player from now on.
func notice() -> void:
	if state == State.CALM:
		_unseen = 0.0
		_last_seen = at
		_go(State.CHASE)
		notices.emit(self)


func _sees(player: Vector2) -> bool:
	# Once it is after the player it does not lose them right at the edge.
	var far := def.sight * 1.4
	if state == State.CALM:
		far = minf(def.hidden_until, def.sight) if def.before == EnemyDef.Before.HIDES else def.sight
	return at.distance_to(player) <= far and (not sees.is_valid() or sees.call(at, player))


func walking_speed() -> float:
	return def.speed * of_phase("speed") * effects.walk() if phase or effects.active else def.speed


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
	var flees := def.walks == EnemyDef.Walks.AWAY or float(health) / def.health <= def.flees_below
	if seen and _pause <= 0.0:
		var next := _pick_attack(far)
		if next:
			_chain = 0
			_begin(next)
			return
	var to := player if seen or _unseen < 1.0 else _last_seen
	if flees:
		# Along the wall rather than against it.
		var away := -_to(player)
		if way_to.is_valid() and sees.is_valid() and not sees.call(at, at + away * 60.0):
			away = away.rotated(PI / 2.0 * _side)
			if not sees.call(at, at + away * 60.0):
				_side = -_side
		velocity = away * walking_speed() if seen else Vector2.ZERO
		facing = away
		return
	if seen and def.keeps_distance > 0.0 and def.walks != EnemyDef.Walks.CIRCLES:
		if far < def.keeps_distance * 0.75:
			velocity = -_to(player) * walking_speed()
			return
		if far < def.keeps_distance:
			return
	if seen and def.walks == EnemyDef.Walks.CIRCLES and not _is_eager():
		var wide := def.keeps_distance if def.keeps_distance > 0.0 else 130.0
		if far < wide * 1.3:
			# Around the player, and back to the circle.
			var around := _to(player).orthogonal() * _side + _to(player) * clampf((far - wide) / 40.0, -1.0, 1.0)
			velocity = around.normalized() * walking_speed()
			if fmod(_age, 5.0) < delta:
				_side = -_side
			return
	# Standing right on top of the player helps nobody.
	if far > def.body + 10.0 or not seen:
		var next_point: Vector2 = way_to.call(at, to) if way_to.is_valid() else to
		if at.distance_to(next_point) > 4.0:
			var way := at.direction_to(next_point)
			if def.walks == EnemyDef.Walks.ZIGZAG and far > 60.0:
				way = way.rotated(sin(_age * 5.0) * 0.95)
			velocity = way * walking_speed()


## One of its attacks could start now, if only the player were near enough.
func _is_eager() -> bool:
	if _pause > 0.0:
		return false
	if def.attacks.is_empty():
		# It attacks by touching: now and then it comes in.
		return fmod(_age, 3.5) < 1.2
	for i in def.attacks.size():
		var it := def.attacks[i] as EnemyAttack
		if it and i < _rests.size() and _rests[i] <= 0.0 and it.is_in_phase(phase) and it.weight > 0.0:
			return true
	return false


func _pick_attack(far: float) -> EnemyAttack:
	var able: Array[EnemyAttack] = []
	var sum := 0.0
	for i in def.attacks.size():
		var it := def.attacks[i] as EnemyAttack
		if it and i < _rests.size() and _rests[i] <= 0.0 and far >= it.from_distance and far <= it.to_distance and it.weight > 0.0 and it.is_in_phase(phase):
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
	velocity = _wander * walking_speed() * 0.4
	if _wander:
		facing = _wander
