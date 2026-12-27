@tool
extends RefCounted
## One fight in an empty room: the enemies with their real EnemyBrain, the player with the real HeroBrain.
## The player is led by a person, or plays alone: how fast it notices an attack and how often it gets away
## depends on how good it is.

enum Skill { PERSON, STANDS, BEGINNER, AVERAGE, GOOD }

const SKILL_NAMES := ["You", "Just stands there", "Beginner", "Average", "Good"]
## Seconds until an attack is noticed.
const NOTICES := {Skill.BEGINNER: 0.5, Skill.AVERAGE: 0.36, Skill.GOOD: 0.25}
## How many of the noticed attacks it tries to get away from.
const CARE := {Skill.BEGINNER: 0.45, Skill.AVERAGE: 0.75, Skill.GOOD: 0.95}
## Seconds it hesitates between two swings.
const HESITATES := {Skill.BEGINNER: 0.45, Skill.AVERAGE: 0.2, Skill.GOOD: 0.06}
const AREA := Rect2(0, 0, 620, 400)
## A fight that takes longer counts as not won.
const LIMIT := 90.0

## Everything that happens; the same rules as in the game.
var fight := Fight.new()
var hero: HeroBrain
var foes: Array[EnemyBrain]:
	get:
		return fight.foes
var skill := Skill.PERSON
var time := 0.0

var _start_health := 1
var _waves: Array[Array] = []
## Number of the wave that comes next.
var _wave := 0
var _swing_wait := 0.0
## Attack of each enemy it has already thought about: true = get away.
var _decided := {}
var _side := 1.0


## waves: [[EnemyDef, ...], ...]; the next one comes when all of the one before are dead.
## numbers: name -> value of game/values.gd, and "kit": what is worn. watched: somebody looks at it.
func _init(waves: Array[Array], player: Skill, numbers: Dictionary, watched := false) -> void:
	skill = player
	fight.shows = watched
	fight.colors = numbers.get("damage_kinds", {})
	fight.is_blocked = _is_outside
	fight.summoned.connect(_on_summoned)
	hero = HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	hero.at = Vector2(AREA.size.x * 0.5, AREA.size.y * 0.85)
	# It begins with full health, also if a helmet gives more of it.
	hero.health = maxi(hero.health, int(hero.numbers["max_health"]))
	fight.set_hero(hero)
	fight.most_health = hero.health
	_start_health = hero.health
	_waves = waves
	_next_wave()


func _next_wave() -> void:
	if _wave >= _waves.size():
		return
	var kinds := _waves[_wave]
	_wave += 1
	for i in kinds.size():
		var def: EnemyDef = kinds[i]
		# Near enough to see the player, on the side where there is more room.
		var sight := minf(def.sight, def.hidden_until) if def.before == EnemyDef.Before.HIDES else def.sight
		var far := clampf(sight * 0.75, 60.0, AREA.size.y * 0.6) * (-1.0 if hero.at.y > AREA.get_center().y else 1.0)
		var apart := minf(def.body * 2.0 + 30.0, AREA.size.x / kinds.size())
		fight.join(EnemyBrain.new(def, _inside(hero.at + Vector2((i - (kinds.size() - 1) / 2.0) * apart, far), def.body)))


func _on_summoned(def: EnemyDef, at: Vector2) -> void:
	var foe := EnemyBrain.new(def, _inside(at, def.body))
	foe.is_called = true
	fight.join(foe)
	foe.notice()


func _is_outside(at: Vector2) -> bool:
	return not AREA.has_point(at)


func is_won() -> bool:
	return _wave >= _waves.size() and not fight.is_anybody_left()


func is_over() -> bool:
	return hero.health <= 0 or is_won() or time > LIMIT


func lost_health() -> int:
	return _start_health - hero.health


## wish: where the person wants to walk.
func step(delta: float, wish := Vector2.ZERO) -> void:
	time += delta
	if _wave < _waves.size() and not fight.is_anybody_left():
		_next_wave()
	if skill >= Skill.BEGINNER and hero.health > 0:
		wish = _think(delta)
	hero.step(delta, wish if hero.health > 0 else Vector2.ZERO)
	hero.at = _inside(hero.at + hero.velocity * delta, hero.body)
	for foe in foes.duplicate():
		foe.step(delta, hero.at, hero.body, hero.health > 0)
		foe.at = _inside(foe.at + foe.velocity * delta, foe.def.body)
	# They do not stand on top of each other.
	var alive := fight.living()
	for a in alive.size():
		for b in range(a + 1, alive.size()):
			var room := alive[a].def.body + alive[b].def.body
			if alive[a].at.distance_squared_to(alive[b].at) >= room * room:
				continue
			var far := alive[a].at.distance_to(alive[b].at)
			if far > 0.01 and not alive[a].is_in_air() and not alive[b].is_in_air():
				var apart := alive[a].at.direction_to(alive[b].at) * (room - far) / 2.0
				alive[a].at = _inside(alive[a].at - apart, alive[a].def.body)
				alive[b].at = _inside(alive[b].at + apart, alive[b].def.body)
	fight.step(delta)


static func _inside(at: Vector2, radius: float) -> Vector2:
	return at.clamp(AREA.position + Vector2(radius, radius), AREA.end - Vector2(radius, radius))


# --- A player that plays alone ------------------------------------------------


## Where to walk; swings and dodges on its own.
func _think(delta: float) -> Vector2:
	_swing_wait -= delta
	for foe in foes:
		if foe.state == EnemyBrain.State.READY and foe.time >= NOTICES[skill]:
			if not _decided.has(foe):
				_decided[foe] = randf() < CARE[skill]
				_side = [-1.0, 1.0].pick_random()
			if _decided[foe] and _is_in_danger(foe):
				return _get_away(foe)
		elif foe.state == EnemyBrain.State.HIT and _decided.get(foe, false) and _is_in_danger(foe):
			# A jump is in the air for a while; walking may be enough.
			if foe.attack.kind != EnemyAttack.Kind.JUMP or foe.attack.hit_time - foe.time < 0.15:
				hero.dodge(_way_out(foe))
			return _way_out(foe)
		elif foe.state != EnemyBrain.State.READY and foe.state != EnemyBrain.State.HIT:
			_decided.erase(foe)
	for shot in fight.shots:
		if shot.by_hero:
			continue
		var to := hero.at - shot.at
		var along := to.dot(shot.way)
		if along > 0.0 and along < shot.speed * 0.45 and absf(to.dot(shot.way.orthogonal())) < shot.size + hero.body + 4.0:
			if shot.care < 0:
				shot.care = int(randf() < CARE[skill])
			if shot.care:
				var side := shot.way.orthogonal() * (1.0 if to.dot(shot.way.orthogonal()) >= 0.0 else -1.0)
				if along < shot.speed * 0.12:
					hero.dodge(side)
				return side
	for mark in fight.marks:
		if mark["by_hero"] or hero.at.distance_to(mark["at"]) > mark["radius"] + hero.body + 5.0:
			continue
		if not mark.has("care"):
			mark["care"] = randf() < CARE[skill]
		if mark["care"] and (mark["is_hot"] or mark["whole"] - mark["left"] >= NOTICES[skill]):
			var out: Vector2 = mark["at"].direction_to(hero.at) if hero.at.distance_to(mark["at"]) > 2.0 else Vector2.RIGHT * _side
			if not mark["is_hot"] and mark["left"] < 0.12:
				hero.dodge(out)
			return out
	var near: EnemyBrain = null
	for foe in foes:
		if not foe.is_untouchable() and (near == null or hero.at.distance_to(foe.at) < hero.at.distance_to(near.at)):
			near = foe
	if near == null:
		return Vector2.ZERO
	var far := hero.at.distance_to(near.at)
	var way := hero.at.direction_to(near.at)
	var next := hero.next_move()
	var is_shot := next.kind == WeaponMove.Kind.SHOT
	var good := hero.reach_of(next) * (0.75 if is_shot else 1.0) + near.def.body - 8.0
	if hero.kit.charged:
		# Holds the button while it walks up to the enemy.
		if hero.is_charged() and far <= hero.reach_of(hero.kit.charged) * 0.9 + near.def.body:
			hero.let_go(way)
			_swing_wait = randf() * HESITATES[skill] * 2.0
			return Vector2.ZERO
		hero.is_holding = hero.is_holding or far > good + 30.0
	if near.is_shielded(way) and far < good + 20.0 and near.def.shield_lets <= 0.0:
		# Waits for the shield to go down, a little to the side.
		return way.orthogonal() * _side
	if far <= good:
		if _swing_wait <= 0.0 and hero.swing(way):
			hero.is_holding = false
			# Within a row of moves nobody hesitates much.
			var pause: float = HESITATES[skill] * (2.0 if hero.kit.moves.size() < 2 or hero._next >= hero.kit.moves.size() else 0.7)
			_swing_wait = hero.move.ready + hero.swing_time(hero.move) + hero.rest_time(hero.move) + randf() * pause
		# Not closer than needed, because touching may hurt; whoever shoots keeps away.
		var least := near.def.body + hero.body + (90.0 if is_shot else 14.0)
		return -way if (is_shot or near.def.touch_damage > 0) and far < least else Vector2.ZERO
	return way


## Would this attack hit it where it stands?
func _is_in_danger(foe: EnemyBrain) -> bool:
	var attack := foe.attack
	if attack == null:
		return false
	match attack.kind:
		EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE:
			return attack.touches(foe.at, foe.facing, foe.def.body, hero.at, hero.body + 5.0)
		EnemyAttack.Kind.DASH:
			var end := foe.at + foe.facing * attack.reach
			return Geometry2D.get_closest_point_to_segment(hero.at, foe.at, end).distance_to(hero.at) < foe.def.body + hero.body + 5.0
		EnemyAttack.Kind.JUMP:
			# Only once it is clear where it lands.
			return foe.state == EnemyBrain.State.HIT and hero.at.distance_to(foe.goal) < attack.reach + hero.body + 5.0
	return false


func _way_out(foe: EnemyBrain) -> Vector2:
	var away := (foe.goal if foe.is_in_air() else foe.at).direction_to(hero.at)
	if foe.attack and foe.attack.kind == EnemyAttack.Kind.DASH:
		away = foe.facing.orthogonal() * _side
	# Not into a wall.
	if _inside(hero.at + away * 40.0, hero.body).distance_to(hero.at) < 20.0:
		away = away.rotated(PI / 2.0 * _side)
	return away


## Walks if there is time enough, otherwise dodges at the last moment.
func _get_away(foe: EnemyBrain) -> Vector2:
	var way := _way_out(foe)
	if foe.attack.ready_time - foe.time < 0.12:
		hero.dodge(way)
	return way


# --- Many fights --------------------------------------------------------------


## One whole fight at once: {won, lost, time, damage_by, damage_of, used, landed}
static func play(waves: Array[Array], player: Skill, numbers: Dictionary) -> Dictionary:
	var trial := new(waves, player, numbers)
	while not trial.is_over():
		trial.step(1.0 / 30.0)
	return {"won": trial.is_won() and trial.hero.health > 0, "lost": trial.lost_health(), "time": trial.time,
		"damage_by": trial.fight.damage_by, "damage_of": trial.fight.damage_of, "used": trial.fight.used, "landed": trial.fight.landed}
