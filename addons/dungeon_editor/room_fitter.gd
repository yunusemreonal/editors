@tool
extends RefCounted
## Puts enemies into rooms until they are as hard as wanted. An average player fights them again and again to find out.

const Measure = preload("res://mechanics/enemies/fight_meter.gd")
const ROUNDS := 12
## Good enough: this share away from what was wanted.
const NEAR := 0.18

## Shared with the screen, so that nothing is fought twice.
var meter: Measure
## Player the enemies are measured with, from EnemyLists.PLAYERS.
var player := Measure.Trial.judge()

## [{room, wish, waves, boss, pool, dice, foes: [keys], best, off, rounds}]
var _jobs: Array[Dictionary] = []


## wish: health the room should cost. pool: keys of the enemies that may be used. The enemies in it are taken out first.
func add(room: DungeonRoom, wish: float, waves: int, boss: bool, pool: Array, number: int) -> void:
	room.things = room.things.filter(func(thing: DungeonThing) -> bool: return thing != null and thing.does() != "enemy")
	if wish <= 0.0 or pool.is_empty() or DungeonLists.things_that("enemy").is_empty():
		_finish(room)
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["foes", number])
	_jobs.append({"room": room, "wish": wish, "waves": maxi(waves, 1), "boss": boss, "pool": pool, "dice": dice, "foes": [], "best": [], "off": INF, "rounds": 0})


func stop() -> void:
	_jobs.clear()


func is_busy() -> bool:
	return not _jobs.is_empty()


func count() -> int:
	return _jobs.size()


func waits_for(room: DungeonRoom) -> bool:
	return _jobs.any(func(job: Dictionary) -> bool: return job["room"] == room)


## What an ordinary room costs on average, but at least a tenth of all health. -1: not known yet, ask again.
func usual(rooms: Dictionary) -> float:
	var costs: Array[float] = []
	var waiting := false
	for key: String in rooms:
		var waves: Array[Array] = rooms[key].waves()
		if waves.is_empty() or rooms[key].kind == "goal":
			continue
		var lost := meter.lost(waves, player)
		if lost < 0.0:
			waiting = true
		else:
			costs.append(lost)
	if waiting:
		return -1.0
	var sum := 0.0
	for one in costs:
		sum += one
	return maxf(sum / maxi(costs.size(), 1), float(meter.numbers.get("health", 6)) / 10.0)


## 1 to 5 by what it costs; 0: no enemies.
func level_of(room: DungeonRoom) -> int:
	var waves := room.waves()
	if waves.is_empty():
		return 0
	var lost := meter.lost(waves, player)
	if lost < 0.0:
		return -1
	return level_for(lost, float(meter.numbers.get("health", 6)))


static func level_for(lost: float, health: float) -> int:
	return clampi(1 + floori(lost / maxf(health, 1.0) * DungeonRoom.LEVELS), 1, DungeonRoom.LEVELS)


## Works for about this long; true if a room is finished.
func work(milliseconds: int) -> bool:
	if _jobs.is_empty():
		return false
	var until := Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < until:
		if _step(_jobs[0]):
			_jobs.pop_front()
			return true
		if meter.is_busy():
			meter.work(maxi(until - Time.get_ticks_msec(), 1))
	return false


## true: this room is done.
func _step(job: Dictionary) -> bool:
	# What each of them costs alone.
	var alone := {}
	for key: String in job["pool"]:
		var foe := EnemyDef.read(key)
		if foe:
			var lost := meter.lost([[foe]] as Array[Array], player)
			if lost < 0.0:
				return false
			alone[key] = maxf(lost, 0.05)
	if alone.is_empty():
		return true
	if job["foes"].is_empty():
		job["foes"] = _guess(job, alone)
	var now := meter.lost(_as_waves(job["foes"], job["waves"]), player)
	if now < 0.0:
		return false
	var off: float = absf(now - job["wish"]) / job["wish"]
	if off < job["off"]:
		job["off"] = off
		job["best"] = job["foes"].duplicate()
	job["rounds"] += 1
	if off > NEAR and job["rounds"] < ROUNDS and _change(job, alone, now):
		return false
	_place(job)
	_finish(job["room"])
	return true


func _guess(job: Dictionary, alone: Dictionary) -> Array:
	var dice: RandomNumberGenerator = job["dice"]
	var result := []
	var left: float = job["wish"]
	if job["boss"]:
		var strongest: String = alone.keys()[0]
		for key: String in alone:
			if alone[key] > alone[strongest]:
				strongest = key
		return [strongest]
	# Two or three kinds are more fun than one of each.
	var kinds := alone.keys()
	for i in range(kinds.size() - 1, 0, -1):
		var other := dice.randi_range(0, i)
		var kept: String = kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kept
	kinds = kinds.filter(func(key: String) -> bool: return alone[key] <= job["wish"] * 1.1)
	if kinds.is_empty():
		kinds = alone.keys()
		kinds.sort_custom(func(a: String, b: String) -> bool: return alone[a] < alone[b])
	# Those that hardly count alone only if there is nobody else.
	var strong := kinds.filter(func(key: String) -> bool: return alone[key] >= job["wish"] * 0.12)
	if strong:
		kinds = [strong[0]] + kinds.filter(func(key: String) -> bool: return key != strong[0])
	kinds = kinds.slice(0, dice.randi_range(1, 3))
	while left > 0.0 and result.size() < _most(job):
		var key: String = kinds[dice.randi_range(0, kinds.size() - 1)]
		result.append(key)
		# Several at once are harder than one after the other.
		left -= alone[key] * (1.0 + 0.25 * result.size() / job["waves"])
	return result


## No more than there is room for.
static func _most(job: Dictionary) -> int:
	var free: int = job["room"].cells().filter(func(at: Vector2i) -> bool: return job["room"].is_safe(at)).size()
	return clampi(free / 6, 1, 14) * job["waves"]


func _change(job: Dictionary, alone: Dictionary, now: float) -> bool:
	var foes: Array = job["foes"]
	var by: float = job["wish"] - now
	if by > 0.0:
		if foes.size() >= _most(job):
			# Full: someone stronger instead of the weakest.
			var weakest := foes.size() - 1
			for i in range(1 if job["boss"] else 0, foes.size()):
				if alone[foes[i]] < alone[foes[weakest]]:
					weakest = i
			var better := alone.keys().filter(func(key: String) -> bool: return alone[key] > alone[foes[weakest]])
			if better.is_empty() or (job["boss"] and foes.size() == 1):
				return false
			better.sort_custom(func(a: String, b: String) -> bool: return absf(alone[a] - by) < absf(alone[b] - by))
			foes[weakest] = better[0]
			return true
		var kinds := {}
		for key: String in foes:
			kinds[key] = true
		# Whoever comes closest to what is missing; helpers of a boss are weak ones.
		var able := alone.keys() if job["boss"] or foes.size() == 1 else kinds.keys()
		if able.all(func(key: String) -> bool: return alone[key] < by * 0.3):
			able = alone.keys()
		able.sort_custom(func(a: String, b: String) -> bool: return absf(alone[a] - by * 0.7) < absf(alone[b] - by * 0.7))
		foes.append(able[0])
		return true
	if foes.size() <= (1 if not job["boss"] else 0):
		# One is already too much: the weakest one that is not used yet.
		var weaker := alone.keys().filter(func(key: String) -> bool: return alone[key] < alone[foes[0]])
		if weaker.is_empty():
			return false
		weaker.sort_custom(func(a: String, b: String) -> bool: return alone[a] > alone[b])
		job["foes"] = [weaker[0]]
		return true
	if job["boss"] and foes.size() == 1:
		# The strongest is too strong: the next one.
		var next := alone.keys().filter(func(key: String) -> bool: return alone[key] < alone[foes[0]])
		if next.is_empty():
			return false
		next.sort_custom(func(a: String, b: String) -> bool: return alone[a] > alone[b])
		foes[0] = next[0]
		return true
	# The one closest to what is too much.
	var worst := 1 if job["boss"] else 0
	for i in range(worst, foes.size()):
		if absf(alone[foes[i]] + by) < absf(alone[foes[worst]] + by):
			worst = i
	foes.remove_at(worst)
	return true


static func _as_waves(foes: Array, waves: int) -> Array[Array]:
	var result: Array[Array] = []
	for i in foes.size():
		var wave := i % waves
		while result.size() <= wave:
			result.append([])
		result[wave].append(EnemyDef.read(foes[i]))
	return result


## Away from the doors and from each other.
func _place(job: Dictionary) -> void:
	var room: DungeonRoom = job["room"]
	var dice: RandomNumberGenerator = job["dice"]
	var standing: Array[Vector2i] = []
	for i in job["best"].size():
		var foe := EnemyDef.read(job["best"][i])
		var best := Vector2i(-1, -1)
		var most := -INF
		for at in room.cells():
			if room.thing_at(at) or not (room.is_safe(at) or foe.flies and room.cell(at) != DungeonRoom.WALL):
				continue
			var near := 9.0
			for door in room.doors:
				near = minf(near, Vector2(door).distance_to(at))
			var worth := minf(near, 5.0) * 2.0 + dice.randf() * 2.5
			if near < 2.5:
				worth -= 20.0
			for other in standing:
				worth += minf(Vector2(other).distance_to(at), 3.0) * 0.8
			if job["boss"] and i == 0:
				worth = near - Vector2(at).distance_to(Vector2(room.size() - Vector2i.ONE) / 2.0) * 0.6
			if worth > most:
				most = worth
				best = at
		if best.x < 0:
			continue
		standing.append(best)
		var made := DungeonThing.new()
		made.kind = DungeonLists.things_that("enemy")[0]
		made.enemy = job["best"][i]
		made.wave = 1 + i % job["waves"]
		made.at = best
		room.things.append(made)


func _finish(room: DungeonRoom) -> void:
	if room.count("enemy") == 0:
		room.closes = false
	room.level = maxi(level_of(room), 0)
