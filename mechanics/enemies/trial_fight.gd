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

var hero: HeroBrain
var foes: Array[EnemyBrain] = []
## {attack, at, way, gone}
var shots: Array[Dictionary] = []
var skill := Skill.PERSON
var time := 0.0
## Name of an attack -> damage it did.
var damage_by := {}

var _start_health := 1
var _waves: Array[Array] = []
## Number of the wave that comes next.
var _wave := 0
var _swing_wait := 0.0
## Attack of each enemy it has already thought about: true = get away.
var _decided := {}
var _side := 1.0


## waves: [[EnemyDef, ...], ...]; the next one comes when all of the one before are dead.
## numbers: name -> value of game/values.gd.
func _init(waves: Array[Array], player: Skill, numbers: Dictionary) -> void:
	skill = player
	hero = HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	hero.at = Vector2(AREA.size.x * 0.5, AREA.size.y * 0.85)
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
		var far := clampf(def.sight * 0.75, 60.0, AREA.size.y * 0.6) * (-1.0 if hero.at.y > AREA.get_center().y else 1.0)
		var apart := minf(def.body * 2.0 + 30.0, AREA.size.x / kinds.size())
		var foe := EnemyBrain.new(def, _inside(hero.at + Vector2((i - (kinds.size() - 1) / 2.0) * apart, far), def.body))
		# No lambdas here: they would hold on to this fight, and it would never be freed.
		foe.hits.connect(_on_hit)
		foe.touched.connect(_on_touched)
		foe.shoots.connect(_on_shot.bind(foes.size()))
		foes.append(foe)


func _on_hit(attack: EnemyAttack, way: Vector2) -> void:
	_hurt(attack.name, attack.damage, way * attack.push)


func _on_touched(damage: int, way: Vector2) -> void:
	_hurt("Touching it", damage, way * 30.0)


func _on_shot(attack: EnemyAttack, way: Vector2, number: int) -> void:
	shots.append({"attack": attack, "at": foes[number].at + way * foes[number].def.body, "way": way, "gone": 0.0})


func _hurt(what: String, damage: int, push: Vector2) -> void:
	var before := hero.health
	if hero.hurt(damage, push):
		damage_by[what] = damage_by.get(what, 0) + before - hero.health


func is_won() -> bool:
	return _wave >= _waves.size() and foes.all(func(foe: EnemyBrain) -> bool: return foe.state == EnemyBrain.State.DEAD)


func is_over() -> bool:
	return hero.health <= 0 or is_won() or time > LIMIT


func lost_health() -> int:
	return _start_health - hero.health


## wish: where the person wants to walk.
func step(delta: float, wish := Vector2.ZERO) -> void:
	time += delta
	if _wave < _waves.size() and foes.all(func(foe: EnemyBrain) -> bool: return foe.state == EnemyBrain.State.DEAD):
		_next_wave()
	if skill >= Skill.BEGINNER and hero.health > 0:
		wish = _think(delta)
	hero.step(delta, wish if hero.health > 0 else Vector2.ZERO)
	hero.at = _inside(hero.at + hero.velocity * delta, hero.body)
	for foe in foes:
		foe.step(delta, hero.at, hero.body, hero.health > 0)
		foe.at = _inside(foe.at + foe.velocity * delta, foe.def.body)
		if hero.sword_touches(foe.at, foe.def.body) and not hero.struck.has(foe) and foe.state != EnemyBrain.State.DEAD:
			hero.struck.append(foe)
			foe.hurt(hero.strike(), hero.at.direction_to(foe.at) * hero.numbers["sword_push"])
	# They do not stand on top of each other.
	for a in foes.size():
		for b in range(a + 1, foes.size()):
			var room := foes[a].def.body + foes[b].def.body
			var far := foes[a].at.distance_to(foes[b].at)
			if far < room and far > 0.01 and foes[a].state != EnemyBrain.State.DEAD and foes[b].state != EnemyBrain.State.DEAD:
				var apart := foes[a].at.direction_to(foes[b].at) * (room - far) / 2.0
				foes[a].at -= apart
				foes[b].at += apart
	_move_shots(delta)


func _move_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		var attack: EnemyAttack = shot["attack"]
		shot["at"] += shot["way"] * attack.shot_speed * delta
		shot["gone"] += attack.shot_speed * delta
		if hero.health > 0 and shot["at"].distance_to(hero.at) < attack.shot_size + hero.body and hero.state != HeroBrain.State.DODGE:
			_hurt(attack.name, attack.damage, shot["way"] * attack.push)
			shots.remove_at(i)
		elif shot["gone"] > attack.reach or not AREA.has_point(shot["at"]):
			shots.remove_at(i)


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
			hero.dodge(_way_out(foe))
			return _way_out(foe)
		elif foe.state != EnemyBrain.State.READY and foe.state != EnemyBrain.State.HIT:
			_decided.erase(foe)
	for shot in shots:
		var to: Vector2 = hero.at - shot["at"]
		var along := to.dot(shot["way"])
		if along > 0.0 and along < shot["attack"].shot_speed * 0.45 and absf(to.dot(shot["way"].orthogonal())) < shot["attack"].shot_size + hero.body + 4.0:
			if not shot.has("care"):
				shot["care"] = randf() < CARE[skill]
			if shot["care"]:
				var side: Vector2 = shot["way"].orthogonal() * (1.0 if to.dot(shot["way"].orthogonal()) >= 0.0 else -1.0)
				if along < shot["attack"].shot_speed * 0.12:
					hero.dodge(side)
				return side
	var near: EnemyBrain = null
	for foe in foes:
		if foe.state != EnemyBrain.State.DEAD and (near == null or hero.at.distance_to(foe.at) < hero.at.distance_to(near.at)):
			near = foe
	if near == null:
		return Vector2.ZERO
	var far := hero.at.distance_to(near.at)
	var good: float = hero.numbers["sword_reach"] + near.def.body - 8.0
	if far <= good:
		if _swing_wait <= 0.0 and hero.swing(hero.at.direction_to(near.at)):
			_swing_wait = hero.numbers["sword_time"] + hero.numbers["sword_rest"] + randf() * HESITATES[skill] * 2.0
		# Not closer than needed, because touching may hurt.
		return near.at.direction_to(hero.at) if near.def.touch_damage > 0 and far < near.def.body + hero.body + 14.0 else Vector2.ZERO
	return hero.at.direction_to(near.at)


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
	return false


func _way_out(foe: EnemyBrain) -> Vector2:
	var away := foe.at.direction_to(hero.at)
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


## One whole fight at once: {won, lost, time, damage_by}
static func fight(waves: Array[Array], player: Skill, numbers: Dictionary) -> Dictionary:
	var trial := new(waves, player, numbers)
	while not trial.is_over():
		trial.step(1.0 / 30.0)
	return {"won": trial.is_won() and trial.hero.health > 0, "lost": trial.lost_health(), "time": trial.time, "damage_by": trial.damage_by}
